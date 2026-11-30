class_name VillageZone
extends Zone
## 시작의 마을 「등불 마을」

const WALL := Color(0.95, 0.9, 0.8)
const WALL2 := Color(0.9, 0.84, 0.72)
const ROOF := Color(0.86, 0.42, 0.3)
const ROOF2 := Color(0.3, 0.5, 0.66)

func build() -> void:
	zone_id = "village"
	title = "등불 마을"
	init_grid(40, 38, false)
	spawn = Vector3(20.5, 0, 20.5)
	env_cfg = {
		"bg": Color(0.3, 0.3, 0.3), "ambient": Color(0.86, 0.9, 1.0), "ambient_energy": 0.36,
		"sun": Color(1.0, 0.9, 0.76), "sun_energy": 0.42, "fog_density": 0.0, "shadow": true, "sun_rot": Vector3(-34, -35, 0),
	}
	var art := Art.tex("props/shrine") != null   # 그림 소품이 준비돼 있으면 상자 모형은 그리지 않는다
	ground(Color(0.55, 0.78, 0.4))
	# 흙길과 광장
	patch(18, 6, 23, 36, Color(0.78, 0.6, 0.4), "dirt")
	patch(8, 15.5, 33, 19, Color(0.78, 0.6, 0.4), "dirt")
	patch(15, 14, 26, 24, Color(0.85, 0.8, 0.72), "paving")
	# 외곽
	block_rect(0, 0, 40, 1)
	block_rect(0, 37, 40, 38)
	block_rect(0, 0, 1, 38)
	block_rect(39, 0, 40, 38)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 46:
		var side := i % 4
		var t := rng.randf_range(2.0, 36.0)
		var pos := Vector3(t, 0, 1.5)
		if side == 1: pos = Vector3(t, 0, 36.5)
		elif side == 2: pos = Vector3(1.5, 0, t)
		elif side == 3: pos = Vector3(38.5, 0, t)
		if absf(pos.x - 20.5) < 3.0 and (side == 0 or side == 1):
			continue
		tree(pos, rng.randf_range(2.6, 3.8), rng.randf())

	# 등불 신전 (가운데 큰 영혼 불꽃)
	if not art: put(Art.box(Vector3(3.0, 0.3, 3.0), Color(0.66, 0.67, 0.72)), Vector3(20.5, 0.15, 16.5))
	if not art: put(Art.box(Vector3(1.6, 0.8, 1.6), Color(0.56, 0.58, 0.64)), Vector3(20.5, 0.6, 16.5))
	if not art: put(Art.box(Vector3(0.9, 1.3, 0.9), Color(0.5, 0.82, 1.0, 0.9), 3.5), Vector3(20.5, 1.6, 16.5))
	block_rect(19, 15, 22, 18)
	var sl := OmniLight3D.new()
	sl.light_color = Color(0.5, 0.78, 1.0)
	sl.light_energy = 0.45
	sl.omni_range = 5.0
	put(sl, Vector3(20.5, 2.6, 17.0))
	npc(Vector3(22.8, 0, 18.5), "사제", {"body": Color(0.5, 0.5, 0.52), "robe": Color(0.5, 0.5, 0.52), "hair": Color(0.85, 0.85, 0.85), "beard": Color(0.85, 0.85, 0.85), "weapon": "staff", "lantern": "lit"}, -0.5)
	add_interact(Vector3(22.8, 0, 18.5), 2.0, "사제와 대화", _talk_priest)

	# 대장간
	house(7, 9, 13, 14, WALL, ROOF2, 2.4, "village/building_blacksmith_blue")
	if not art: put(Art.box(Vector3(1.0, 0.8, 1.0), Color(1.0, 0.45, 0.15), 2.5), Vector3(13.8, 0.4, 12.5))
	set_block(13, 12, true)
	var fl := OmniLight3D.new()
	fl.light_color = Color(1.0, 0.55, 0.25)
	fl.light_energy = 0.5
	fl.omni_range = 6.0
	put(fl, Vector3(13.8, 1.4, 13.2))
	npc(Vector3(12.5, 0, 15.0), "대장장이", {"body": Color(0.3, 0.22, 0.16), "skin": Color(0.75, 0.56, 0.44), "hair": Color(0.15, 0.12, 0.1), "beard": Color(0.15, 0.12, 0.1), "weapon": "hammer"})
	add_interact(Vector3(12.5, 0, 15.0), 2.0, "대장장이와 대화", _talk_smith)

	# 잡화점
	house(27, 9, 33, 14, WALL2, ROOF, 2.4, "village/building_tavern_red")
	if not art: put(Art.box(Vector3(2.4, 0.7, 0.8), Color(0.36, 0.26, 0.18)), Vector3(29.5, 0.35, 14.6))
	if not art: put(Art.box(Vector3(0.3, 0.3, 0.3), Color(0.8, 0.2, 0.2)), Vector3(28.8, 0.85, 14.6))
	if not art: put(Art.box(Vector3(0.3, 0.3, 0.3), Color(0.3, 0.5, 0.9)), Vector3(29.4, 0.85, 14.6))
	block_rect(28, 14, 31, 15)
	npc(Vector3(31.5, 0, 15.2), "상인", {"body": Color(0.55, 0.3, 0.3), "belt": Color(0.8, 0.65, 0.3), "hair": Color(0.4, 0.25, 0.15), "legs": Color(0.25, 0.3, 0.45)})
	add_interact(Vector3(31.5, 0, 15.2), 2.0, "상인과 거래", _talk_merchant)

	# 서고 탑
	if not art: put(Art.box(Vector3(3.4, 5.0, 3.4), Color(0.84, 0.82, 0.78)), Vector3(32, 2.5, 22))
	if not art: put(Art.cyl(2.6, 2.2, ROOF2, 0.0, 0.1), Vector3(32, 6.1, 22))
	if not art: put(Art.box(Vector3(0.9, 1.5, 0.1), Color(0.22, 0.15, 0.1)), Vector3(32, 0.75, 23.75))
	if not art: put(Art.box(Vector3(0.5, 0.6, 0.1), Color(0.5, 0.82, 1.0), 2.0), Vector3(32, 3.4, 23.75))
	block_rect(30, 20, 34, 24)
	npc(Vector3(29.5, 0, 24.5), "학자", {"body": Color(0.25, 0.22, 0.3), "robe": Color(0.25, 0.22, 0.3), "hair": Color(0.3, 0.2, 0.14), "eyes": Color(0.6, 0.85, 1.0)}, 0.4)
	add_interact(Vector3(29.5, 0, 24.5), 2.0, "학자와 대화", _talk_scholar)

	# 창고
	house(5, 20, 10, 25, WALL2, ROOF2, 2.0)
	for i in 3:
		if not art: put(Art.box(Vector3(0.8, 0.8, 0.8), Color(0.4, 0.3, 0.2)), Vector3(10.6, 0.4, 21.0 + i * 0.9))
	block_rect(10, 20, 11, 24)
	npc(Vector3(11.8, 0, 24.5), "창고지기", {"body": Color(0.35, 0.36, 0.3), "hair": Color(0.5, 0.4, 0.3), "legs": Color(0.3, 0.25, 0.2)}, 0.3)
	add_interact(Vector3(11.8, 0, 24.5), 2.0, "창고지기와 대화", _talk_storage)

	# 훈련터
	patch(12, 27, 19, 32, Color(0.78, 0.6, 0.4), "dirt")
	fence(12, 32.2, 19, 32.2)
	fence(11.8, 27, 11.8, 32.2)
	for i in 3:
		var dp := Vector3(13.5 + i * 2.0, 0, 30.5)
		if not art: put(Art.box(Vector3(0.14, 1.4, 0.14), Color(0.36, 0.26, 0.18)), dp + Vector3(0, 0.7, 0))
		if not art: put(Art.box(Vector3(0.6, 0.6, 0.4), Color(0.75, 0.65, 0.4)), dp + Vector3(0, 1.0, 0))
		if not art: put(Art.box(Vector3(0.36, 0.36, 0.36), Color(0.75, 0.65, 0.4)), dp + Vector3(0, 1.5, 0))
		set_block(int(dp.x), int(dp.z), true)
	npc(Vector3(16.5, 0, 26.5), "교관", {"body": Color(0.5, 0.52, 0.56), "helm": Color(0.5, 0.52, 0.56), "beard": Color(0.6, 0.6, 0.6), "weapon": "sword", "blade": Color(0.5, 0.36, 0.22), "cloak": Color(0.4, 0.15, 0.15)})
	add_interact(Vector3(16.5, 0, 26.5), 2.0, "교관과 대화", _talk_trainer)

	# 의뢰 게시판
	if not art: put(Art.box(Vector3(0.14, 1.6, 0.14), Color(0.3, 0.22, 0.16)), Vector3(25.0, 0.8, 26.5))
	if not art: put(Art.box(Vector3(0.14, 1.6, 0.14), Color(0.3, 0.22, 0.16)), Vector3(27.0, 0.8, 26.5))
	if not art: put(Art.box(Vector3(2.2, 1.0, 0.1), Color(0.42, 0.32, 0.22)), Vector3(26.0, 1.2, 26.5))
	if not art: put(Art.box(Vector3(0.5, 0.6, 0.05), Color(0.85, 0.8, 0.65)), Vector3(25.6, 1.25, 26.58))
	if not art: put(Art.box(Vector3(0.5, 0.4, 0.05), Color(0.85, 0.8, 0.65)), Vector3(26.5, 1.2, 26.58))
	block_rect(25, 26, 28, 27)
	add_label(Vector3(26.0, 2.0, 26.5), "의뢰 게시판")
	add_interact(Vector3(26.0, 0, 27.5), 1.8, "게시판 보기", _talk_board)

	# 일반 집
	house(3, 29, 8, 34, WALL, ROOF)
	house(31, 29, 36, 34, WALL, ROOF)
	house(3, 3, 8, 7, WALL2, ROOF2)
	house(32, 3, 37, 7, WALL, ROOF)

	# 폐성당 (미궁 입구)
	if not art: put(Art.box(Vector3(4.5, 5.5, 4.0), Color(0.6, 0.61, 0.67)), Vector3(15.0, 2.75, 3.5))
	if not art: put(Art.box(Vector3(4.5, 4.0, 4.0), Color(0.6, 0.61, 0.67)), Vector3(26.0, 2.0, 3.5))
	if not art: put(Art.box(Vector3(6.6, 1.2, 4.0), Color(0.6, 0.61, 0.67)), Vector3(20.5, 4.6, 3.5))
	if not art: put(Art.prism(Vector3(5.0, 2.4, 4.4), Color(0.36, 0.44, 0.6)), Vector3(15.0, 6.7, 3.5))
	if not art: put(Art.box(Vector3(4.2, 4.0, 0.3), Color(0.12, 0.14, 0.24)), Vector3(20.5, 2.0, 2.2))
	block_rect(12, 1, 18, 6)
	block_rect(23, 1, 29, 6)
	block_rect(18, 1, 23, 4)
	portal_visual(Vector3(20.5, 0, 4.8), Color(0.45, 0.6, 1.0))
	lamp(Vector3(18.5, 0, 7.5), true)
	lamp(Vector3(23.5, 0, 7.5))
	npc(Vector3(22.8, 0, 8.5), "문지기", {"body": Color(0.2, 0.2, 0.24), "hood": Color(0.14, 0.14, 0.17), "skin": Color(0.5, 0.45, 0.42), "cloak": Color(0.14, 0.14, 0.17), "weapon": "halberd", "lantern": "lit"}, -0.3)
	add_label(Vector3(20.5, 3.4, 4.8), "미궁 입구", Color(0.6, 0.8, 1.0))
	add_interact(Vector3(20.5, 0, 5.6), 2.2, "미궁으로 내려가기", _enter_dungeon)
	add_interact(Vector3(22.8, 0, 8.5), 1.6, "문지기와 대화", _talk_gate)

	# 남문 → 묘지 들판
	if not art: put(Art.box(Vector3(0.6, 3.0, 0.6), Color(0.62, 0.63, 0.68)), Vector3(18.0, 1.5, 35.5))
	if not art: put(Art.box(Vector3(0.6, 3.0, 0.6), Color(0.62, 0.63, 0.68)), Vector3(23.0, 1.5, 35.5))
	if not art: put(Art.box(Vector3(5.6, 0.5, 0.6), Color(0.62, 0.63, 0.68)), Vector3(20.5, 3.2, 35.5))
	block_rect(17, 35, 19, 36)
	block_rect(22, 35, 24, 36)
	block_rect(19, 37, 22, 38, false)
	portal_visual(Vector3(20.5, 0, 36.0), Color(0.6, 0.75, 0.6))
	add_label(Vector3(20.5, 3.9, 35.5), "남문 · 묘지 들판", Color(0.75, 0.9, 0.75))
	add_interact(Vector3(20.5, 0, 35.6), 2.2, "묘지 들판으로 나가기", _go_field)

	# 꾸밈: 덤불·꽃·통
	for bp: Vector3 in [Vector3(6.6, 0, 14.6), Vector3(13.4, 0, 9.4), Vector3(26.5, 0, 14.5), Vector3(33.5, 0, 14.4), Vector3(4.6, 0, 25.6), Vector3(2.6, 0, 34.5), Vector3(8.6, 0, 34.4), Vector3(30.5, 0, 34.5), Vector3(36.6, 0, 34.4), Vector3(8.5, 0, 7.5), Vector3(31.5, 0, 7.5), Vector3(29.6, 0, 19.6), Vector3(34.5, 0, 24.6)]:
		bush(bp, 1.0 + 0.2 * sin(bp.x))
	var fcols := [Color(0.95, 0.45, 0.5), Color(0.98, 0.85, 0.35), Color(0.75, 0.6, 0.95), Color(0.95, 0.95, 0.95)]
	var fi := 0
	for fp: Vector3 in [Vector3(14.2, 0, 13.2), Vector3(26.8, 0, 13.0), Vector3(14.0, 0, 25.0), Vector3(27.2, 0, 24.8), Vector3(9.5, 0, 28.0), Vector3(28.0, 0, 31.0), Vector3(5.5, 0, 16.5), Vector3(35.0, 0, 18.0), Vector3(16.5, 0, 34.0), Vector3(24.5, 0, 34.0), Vector3(16.8, 0, 9.5), Vector3(24.4, 0, 10.5), Vector3(36.0, 0, 26.5), Vector3(4.0, 0, 11.0)]:
		flowers(fp, fcols[fi % 4])
		fi += 1
	barrel(Vector3(26.5, 0, 9.5))
	barrel(Vector3(13.5, 0, 9.6))
	barrel(Vector3(33.6, 0, 9.5))
	fence(3, 28.2, 8, 28.2)
	fence(31, 28.2, 36, 28.2)
	if Zone.has_models():
		# 등불 신전: 돌 단 위의 제단과 영혼 불꽃
		put(Art.cyl(2.3, 0.3, Color(0.62, 0.63, 0.66)), Vector3(20.5, 0.15, 16.5))
		put(Art.cyl(1.6, 0.3, Color(0.7, 0.71, 0.74)), Vector3(20.5, 0.45, 16.5))
		model("grave/shrine_candles", Vector3(20.5, 0.6, 16.5), 1.25, 45.0)
		var orb := Art.ball(0.42, Color(0.55, 0.85, 1.0), 1.25)
		var om := StandardMaterial3D.new()
		om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		om.albedo_color = Color(0.62, 0.9, 1.0)
		orb.material_override = om
		put(orb, Vector3(20.5, 3.35, 16.5))
		var ol := OmniLight3D.new()
		ol.light_color = Color(0.55, 0.82, 1.0)
		ol.light_energy = 0.8
		ol.omni_range = 5.0
		put(ol, Vector3(20.5, 3.4, 16.5))
		for la: float in [45.0, 135.0, 225.0, 315.0]:
			model("grave/lantern_standing", Vector3(20.5 + cos(deg_to_rad(la)) * 1.95, 0.3, 16.5 + sin(deg_to_rad(la)) * 1.95), 0.8, la)
		# 서고 탑
		model("village/building_tower_A_blue", Vector3(32, 0, 22), 4.2, 0.0, true)
		# 미궁 입구: 지하 묘당과 무너진 성당
		model("grave/crypt", Vector3(20.5, 0, 1.2), 0.82, 0.0)
		model("village/building_destroyed", Vector3(15.0, 0, 3.5), 3.6, 0.0, true)
		model("village/building_church_blue", Vector3(26.0, 0, 3.4), 4.6, 0.0, true)
		model("grave/pillar", Vector3(17.6, 0, 6.6), 0.8)
		model("grave/pillar", Vector3(23.4, 0, 6.6), 0.8)
		# 남문
		model("grave/arch_gate", Vector3(20.5, 0, 35.6), 1.15, 0.0)
		fence(8, 35.6, 17.6, 35.6)
		fence(23.4, 35.6, 33, 35.6)
		# 대장간 앞마당
		model("village/weaponrack", Vector3(13.9, 0, 13.6), 5.0, -30.0)
		model("village/resource_lumber", Vector3(6.2, 0, 15.0), 3.0, 20.0)
		model("village/wheelbarrow", Vector3(9.5, 0, 15.2), 4.0, 120.0)
		model("village/bucket_water", Vector3(13.2, 0, 14.6), 5.0)
		# 잡화점 앞 가판
		model("village/tent", Vector3(29.6, 0, 15.0), 3.4, 0.0)
		model("village/crate_long_A", Vector3(28.4, 0, 15.6), 4.0, 10.0)
		model("village/crate_open", Vector3(30.6, 0, 15.7), 4.0, -15.0)
		model("village/sack", Vector3(27.6, 0, 15.2), 5.0, 40.0)
		# 창고 옆 짐
		model("village/crate_A_big", Vector3(10.6, 0, 21.2), 4.4, 10.0)
		model("village/crate_B_big", Vector3(10.7, 0, 22.3), 4.4, -8.0)
		model("village/crate_A_small", Vector3(10.6, 0.92, 21.7), 4.4, 30.0)
		model("village/barrel", Vector3(10.6, 0, 23.4), 4.6)
		model("village/pallet", Vector3(11.4, 0, 20.4), 4.0, 15.0)
		# 훈련터
		for i in 3:
			model("village/target", Vector3(13.5 + i * 2.0, 0, 30.5), 5.0, 180.0)
		model("village/weaponrack", Vector3(18.2, 0, 28.0), 5.0, 90.0)
		# 광장 꾸밈
		model("grave/bench", Vector3(16.4, 0, 21.5), 0.8, 90.0)
		model("grave/bench", Vector3(24.6, 0, 21.5), 0.8, -90.0)
		model("village/building_well_blue", Vector3(24.6, 0, 26.0), 3.2, 0.0, true)
		set_block(24, 25, true)
		set_block(24, 26, true)
		prop("board", Vector3(26.6, 0, 26.9), 2.6, 0.7)
	elif art:
		prop("shrine", Vector3(21.9, 0, 17.9), 5.2, 1.6)
		prop("library", Vector3(33.6, 0, 23.6), 8.5, 1.6)
		prop("crypt", Vector3(22.6, 0, 4.4), 8.5, 2.4)
		prop("pillar", Vector3(13.5, 0, 6.5), 2.6, 0.6)
		prop("pillar", Vector3(27.5, 0, 6.3), 2.6, 0.6, true)
		prop("board", Vector3(26.6, 0, 26.9), 2.6, 0.7)
		prop("forge", Vector3(14.4, 0, 13.2), 2.8, 0.9)
		prop("stall", Vector3(30.6, 0, 15.2), 3.4, 1.1)
		prop("crates", Vector3(10.8, 0, 23.6), 1.8, 0.7)
		prop("crates", Vector3(10.7, 0, 21.4), 1.6, 0.6, true)
		for i in 3:
			prop("dummy", Vector3(13.5 + i * 2.0, 0, 30.5), 2.1, 0.35, i == 1)
		prop("lantern", Vector3(18.0, 0, 35.5), 2.8, 0.35)
		prop("lantern", Vector3(23.0, 0, 35.5), 2.8, 0.35)
	if not Zone.has_models() and prop("tower", Vector3(8.5, 0, 12.0), 7.0, 1.2):
		block_rect(7, 11, 10, 13)
	for rp: Vector3 in [Vector3(14.3, 0, 22.6), Vector3(24.6, 0, 13.4), Vector3(9.5, 0, 19.6), Vector3(27.0, 0, 28.5)]:
		if Zone.has_models():
			model("village/rock_single_E", rp, 4.0, rp.x * 40.0)
			model("village/rock_single_C", rp + Vector3(0.9, 0, 0.3), 3.0, rp.z * 30.0)
			set_block(int(rp.x), int(rp.z), true)
		elif prop("rock", rp, 1.5, 0.7, int(rp.x) % 2 == 0):
			set_block(int(rp.x), int(rp.z), true)
	# 가로등
	lamp(Vector3(15.5, 0, 19.5), true)
	lamp(Vector3(25.5, 0, 19.5), true)
	lamp(Vector3(17.5, 0, 28.5))
	lamp(Vector3(23.5, 0, 31.5), true)
	lamp(Vector3(10.5, 0, 17.5))
	lamp(Vector3(30.5, 0, 17.5))

func _talk_priest() -> void:
	main.hud.show_dialog("사제", "어서 오게, 등불을 든 자여.\n하늘의 빛이 꺼진 뒤로, 우리는 영혼을 랜턴에 담아 어둠을 버티고 있다네.\n자네의 불꽃이 흐려졌다면 내가 다시 밝혀 주지.", [
		["등불 밝히기 (생명력 회복)", _priest_heal],
		["닫기", Callable()],
	])

func _priest_heal() -> void:
	Game.heal(99999.0)
	Game.save()
	Game.message.emit("랜턴이 다시 환하게 타오릅니다. (저장됨)", Color(0.55, 0.85, 1.0))

func _talk_trainer() -> void:
	main.hud.show_dialog("교관", "신참이군. 기본만 알려 주지.\n\n· 왼쪽 화면을 누른 채 끌면 이동한다.\n· 큰 칼 단추를 누르고 있으면 가까운 적을 계속 벤다.\n· 방패 단추는 누르는 동안 막는다. 적이 치는 순간에 맞춰 막으면 「완벽한 방어」다.\n· 싸우다 보면 검기 구슬이 찬다. 3개가 모이면 「검신 각성」을 써라.\n· 들판에서는 「자동」으로 사냥할 수 있지만, 미궁에서는 네 손으로 싸워야 한다.", [["알겠습니다", Callable()]])

func _talk_smith() -> void:
	main.hud.show_dialog("대장장이", "…강화 화로는 아직 손보는 중이네.\n좋은 재료를 구해 오면 그때 다시 오게. (준비 중)", [["닫기", Callable()]])

func _talk_scholar() -> void:
	main.hud.show_dialog("학자", "미궁에서 오래된 스킬북을 찾으면 꼭 가져와 주세요!\n제가 읽는 법을 알려 드릴게요. (스킬북은 준비 중)", [["닫기", Callable()]])

func _talk_storage() -> void:
	main.hud.show_dialog("창고지기", "짐 맡길 자리는 곧 마련할 걸세. (창고는 준비 중)", [["닫기", Callable()]])

func _talk_board() -> void:
	main.hud.show_dialog("의뢰 게시판", "「무덤 쥐가 너무 늘었습니다. 도와주세요.」\n「미궁 5층에서 무덤지기를 봤다는 소문…」\n\n(의뢰 기능은 준비 중)", [["닫기", Callable()]])

func _talk_merchant() -> void:
	main.hud.show_shop()

func _talk_gate() -> void:
	main.hud.show_dialog("문지기", "성당 지하로 내려가면 미궁이다.\n아래는 어둡다. 네 랜턴 불빛이 닿는 곳만 보일 것이다.\n5층마다 강한 놈이 지키고 있으니 물약을 챙겨라.", [
		["미궁 1층으로 내려간다", _enter_dungeon],
		["아직 준비가 안 됐다", Callable()],
	])

func _enter_dungeon() -> void:
	main.goto_zone("dungeon", 1)

func _go_field() -> void:
	main.goto_zone("field")
