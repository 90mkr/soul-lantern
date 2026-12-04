class_name HomeZone
extends DungeonZone
## 은신처(홈). 마을 대신 쓰는 작은 방 하나: 창고·상인·짐꾼·교관·미궁 문이 모두 몇 걸음 안에 있다.
## 안 고른 영웅들은 방 안에서 쉬고 있다.

## (12-04 팀장님) 네모 방 폐기 → 둥근 홀. 알비온·롤처럼 칸 모양이 겉으로 드러나지 않게:
## 안쪽 길 찾기는 1m 칸 그대로, 보이는 벽·바닥만 둥글게 그린다. 1단계 뼈대(임시 색), 이슈 #35.
const R_HALL := 10.0          # 홀 반지름 (지름 20m)
const R_WALK := 9.2           # 칸 가운데가 이 안이면 걸을 수 있음
const WALL_T := 0.6           # 벽 두께
const WALL_H_BACK := 2.2      # 뒤쪽(북쪽) 벽 높이
const WALL_H_FRONT := 0.9     # 앞쪽(남쪽) 벽 높이 — 카메라 쪽이라 캐릭터를 가리지 않게
const GATE_X := 2.5           # 두 문: 가운데에서 좌우 2.5m
const GATE_W := 2.6           # 문 자리 벽 틈 폭
const HEARTH_R := 1.2         # 화로: 이 안은 못 지나감
const RUG_R := 2.5            # 깔개 반지름 (지름 5m)
const C := Vector3(13, 0, 13) # 홀 가운데 (격자 26×26)
const YAW := 45.0             # 카메라가 45° 돌아 있어서, 배치도 그만큼 돌려 「문이 화면 위 가운데」에 오게 한다

## 배치 좌표(가운데 기준, -z = 화면 위쪽) → 세계 좌표
func L(v: Vector3) -> Vector3:
	return C + R(v)

func R(v: Vector3) -> Vector3:
	return v.rotated(Vector3.UP, deg_to_rad(YAW))

func build() -> void:
	zone_id = "village"   # 「안전한 곳」을 뜻하는 내부 이름 (예전 마을과 같은 취급)
	is_dark = false
	title = "은신처"
	env_cfg = {
		"bg": Color(0.07, 0.07, 0.09), "ambient": Color(1.0, 0.93, 0.84), "ambient_energy": 0.55,
		"sun": Color(1.0, 0.92, 0.8), "sun_energy": 0.5, "fog_density": 0.0,
		"shadow": true, "sun_rot": Vector3(-48, -30, 0),
	}
	init_grid(26, 26, true)
	for z in gh:
		for x in gw:
			if Vector2(x + 0.5 - C.x, z + 0.5 - C.z).length() < R_WALK:
				set_block(x, z, false)
	# 문 앞 칸은 벽 안쪽까지 열어 둔다
	for gx: float in [-GATE_X, GATE_X]:
		var gp := L(Vector3(gx, 0, -R_HALL + 0.6))
		for z in gh:
			for x in gw:
				if Vector2(x + 0.5 - gp.x, z + 0.5 - gp.z).length() < 1.2:
					set_block(x, z, false)
	spawn = L(Vector3(0, 0, 4))
	_build_round()
	# ── 미궁 문 (북쪽 왼쪽) · 황야 문 (북쪽 오른쪽) ──
	var gate := L(Vector3(-GATE_X, 0, -R_HALL + 0.3))
	model("grave/arch_gate", gate, 0.62, 0.0 + YAW)
	portal_visual(gate + R(Vector3(0, 0, 0.3)), Color(0.55, 0.8, 1.0))
	add_label(gate + R(Vector3(0, 3.2, 0.6)), "미궁 문", Color(0.7, 0.88, 1.0))
	add_interact(gate + R(Vector3(0, 0, 1.2)), 2.0, "출격 준비 · 어둠의 미궁 (영웅 고르기)", _go_raid)
	var gate2 := L(Vector3(GATE_X, 0, -R_HALL + 0.3))
	model("grave/arch_gate", gate2, 0.62, 0.0 + YAW)
	portal_visual(gate2 + R(Vector3(0, 0, 0.3)), Color(0.85, 0.95, 0.55))
	add_label(gate2 + R(Vector3(0, 3.2, 0.6)), "황야 문", Color(0.9, 0.95, 0.65))
	add_interact(gate2 + R(Vector3(0, 0, 1.2)), 2.0, "출격 준비 · 황야 (영웅 고르기)", _go_wilds)
	_light(gate + R(Vector3(0, 1.6, 1.0)), Color(0.55, 0.75, 1.0), 1.0, 4.5)
	_light(gate2 + R(Vector3(0, 1.6, 1.0)), Color(0.7, 1.0, 0.5), 1.0, 4.5)
	# ── 창고 (왼쪽 위) ──
	var st := L(Vector3(-6.5, 0, -6))
	model("dungeon/chest_gold", st, 0.75, 45.0 + YAW)
	set_block(int(st.x), int(st.z), true)
	model("dungeon/crates_stacked", st + R(Vector3(-0.6, 0, -1.3)), 0.55, 30.0 + YAW)
	model("dungeon/barrel_small", st + R(Vector3(-1.7, 0, 0.2)), 0.8)
	model("dungeon/barrel_small", st + R(Vector3(-1.4, 0, 1.0)), 0.8)
	add_label(st + R(Vector3(0, 1.7, 0)), "창고", Color(1.0, 0.86, 0.5))
	add_interact(st, 2.0, "창고 열기", _open_stash)
	# ── 상인 (오른쪽 위) ──
	var mc := L(Vector3(6.5, 0, -6))
	model("village/tent", mc + R(Vector3(0.6, 0, -0.6)), 3.0, -135.0 + YAW)
	model("village/crate_open", mc + R(Vector3(-0.9, 0, -0.9)), 3.6, 10.0 + YAW)
	model("village/sack", mc + R(Vector3(1.4, 0, 0.6)), 4.4, 40.0 + YAW)
	npc(mc + R(Vector3(-0.5, 0, 0.6)), "상인", {}, -0.5)
	add_interact(mc + R(Vector3(-0.5, 0, 0.6)), 1.9, "상인과 거래", _talk_merchant)
	# ── 영혼 제련소 (오른쪽): 영혼 제련사 모르칸 ──
	var mk := L(Vector3(8.5, 0, 1))
	model("grave/shrine_candles", mk, 0.75, -90.0 + YAW)
	set_block(int(mk.x), int(mk.z), true)
	model("grave/lantern_standing", mk + R(Vector3(-0.2, 0, -1.5)), 0.9)
	model("grave/lantern_standing", mk + R(Vector3(-0.2, 0, 1.5)), 0.9)
	_light(mk + R(Vector3(-0.8, 1.6, 0)), Color(0.68, 0.48, 1.0), 1.4, 5.5)
	npc(mk + R(Vector3(-1.4, 0, 0)), "영혼 제련사 모르칸", {}, -1.0)
	add_interact(mk + R(Vector3(-1.4, 0, 0)), 1.9, "모르칸: 소울 랜턴 강화", _talk_morkan)
	# ── 연금술 작업대 (왼쪽, 모르칸 맞은편) — 12-04 이슈 #36: 재료로 치유 물약을 만든다 ──
	var al := L(Vector3(-8.6, 0, -0.6))
	model("village/crate_A_big", al, 3.2, 20.0 + YAW)
	set_block(int(al.x), int(al.z), true)
	model("village/bucket_water", al + R(Vector3(0.1, 0.62, 0)), 3.0)
	model("grave/candle_triple", al + R(Vector3(-0.3, 0.62, 0.45)), 0.9)
	model("dungeon/barrel_small", al + R(Vector3(-0.5, 0, -1.4)), 0.8)
	model("village/sack", al + R(Vector3(-0.4, 0, 1.4)), 4.0, -30.0 + YAW)
	_light(al + R(Vector3(0.9, 1.5, 0)), Color(0.55, 1.0, 0.6), 1.1, 5.0)
	npc(al + R(Vector3(1.3, 0, 0)), "연금술사", {}, 1.0)
	add_label(al + R(Vector3(0, 1.9, 0)), "연금술 작업대", Color(0.7, 1.0, 0.7))
	add_interact(al + R(Vector3(1.3, 0, 0)), 1.9, "연금술사: 치유 물약 만들기", _talk_alchemist)
	# ── 훈련 자리 (왼쪽 아래) ──
	var tr := L(Vector3(-7, 0, 4))
	model("village/weaponrack", tr + R(Vector3(-0.6, 0, -1.6)), 4.6, 60.0 + YAW)
	for i in 2:
		var tp := tr + R(Vector3(0.4 + i * 1.3, 0, 0.3 + i * 1.0))
		model("village/target", tp, 4.6, 60.0 + YAW)
		set_block(int(tp.x), int(tp.z), true)
	npc(L(Vector3(-5, 0, 5)), "교관", {}, 0.4)
	add_interact(L(Vector3(-5, 0, 5)), 1.7, "교관: 능력 올리기 · 조언", _talk_trainer)
	# ── 쉼터 (오른쪽 아래): 안 고른 영웅들이 쉬고 있다 ──
	var rs := L(Vector3(5.5, 0, 6.5))
	model("grave/bench", rs + R(Vector3(-0.8, 0, 0.6)), 0.8, 30.0 + YAW)
	model("grave/bench", rs + R(Vector3(1.0, 0, -0.6)), 0.8, 30.0 + YAW)
	model("dungeon/banner_red", L(Vector3(7.2, 0.2, 6.9)), 0.6, -135.0 + YAW)
	model("grave/lantern_standing", rs + R(Vector3(-2.2, 0, 1.6)), 0.9)
	_light(rs + R(Vector3(-2.2, 1.2, 1.4)), Color(1.0, 0.8, 0.5), 0.8, 4.5)
	var cur := String(Game.p.get("hero", "knight"))
	var seats := [rs + R(Vector3(-1.6, 0, -0.6)), rs + R(Vector3(0.0, 0, -1.6)), rs + R(Vector3(0.2, 0, 1.2))]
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

## 둥근 홀 (2단계 질감: 돌바닥·돌벽·나무·깔개): 바닥 원판 · 깔개 · 화로 · 둥근 벽(뒤 높고 앞 낮게) · 나무 기둥 · 벽 횃불
func _build_round() -> void:
	var fl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = R_HALL
	cm.bottom_radius = R_HALL
	cm.height = 0.1
	cm.radial_segments = 64
	fl.mesh = cm
	fl.material_override = Art.tex_mat("hideout_floor", Color(0.86, 0.83, 0.8), 4.0)   # 2단계: 손그림 돌바닥 (4m마다 반복)
	put(fl, C + Vector3(0, -0.05, 0))
	# 깔개: 룬 무늬 둥근 천 (그림 하나를 바닥에 눕힘, 둥근 바깥은 투명)
	var rug := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(RUG_R * 2.0, RUG_R * 2.0)
	qm.orientation = PlaneMesh.FACE_Y
	rug.mesh = qm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_texture = Art.tex("tex/hideout_rug")
	rmat.albedo_color = Color(1, 0.96, 0.92) if rmat.albedo_texture else Color(0.55, 0.22, 0.14)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	rmat.alpha_scissor_threshold = 0.5
	rmat.roughness = 1.0
	rmat.metallic_specular = 0.0
	rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	rug.material_override = rmat
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rug.rotation.y = deg_to_rad(YAW)
	put(rug, C + Vector3(0, 0.012, 0))
	# 화로: 돌 테두리 + 불
	var hstone := Art.tex_mat("hideout_wall", Color(0.92, 0.88, 0.84), 1.2)
	for i in 10:
		var a := TAU * float(i) / 10.0
		var stn := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.55, 0.32, 0.4)
		stn.mesh = sb
		stn.material_override = hstone
		stn.rotation.y = -a
		put(stn, C + Vector3(cos(a) * 0.95, 0.16, sin(a) * 0.95))
	var fire := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.0
	fm.bottom_radius = 0.45
	fm.height = 0.9
	fire.mesh = fm
	fire.material_override = Art.mat(Color(1.0, 0.62, 0.2), 0.0, true)
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(fire, C + Vector3(0, 0.45, 0))
	_light(C + Vector3(0, 1.4, 0), Color(1.0, 0.7, 0.4), 1.1, 8.0)
	for z in gh:
		for x in gw:
			if Vector2(x + 0.5 - C.x, z + 0.5 - C.z).length() < HEARTH_R:
				set_block(x, z, true)
	# 둥근 벽: 72조각. 높이는 뒤(북) 2.2m → 앞(남) 0.9m로 부드럽게
	var n := 72
	var seg := TAU * (R_HALL + WALL_T * 0.5) / float(n) + 0.04
	var wall_mat := Art.tex_mat("hideout_wall", Color(1, 0.97, 0.92), 2.5)   # 2단계: 손그림 돌벽
	var wood := Art.tex_mat("hideout_wood", Color(1, 0.95, 0.9), 1.5)        # 2단계: 손그림 나무
	for i in n:
		var a := TAU * (float(i) + 0.5) / float(n)
		var dir := Vector3(cos(a), 0, sin(a))
		var p := R(dir * (R_HALL + WALL_T * 0.5))
		var lp := dir * (R_HALL + WALL_T * 0.5)
		if dir.z < 0.0 and absf(absf(lp.x) - GATE_X) < GATE_W * 0.5:
			continue   # 문 자리
		var h := (WALL_H_BACK + WALL_H_FRONT) * 0.5 - (WALL_H_BACK - WALL_H_FRONT) * 0.5 * dir.z
		var w := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(seg, h, WALL_T)
		w.mesh = bm
		w.material_override = wall_mat
		w.rotation.y = -a - PI * 0.5 + deg_to_rad(YAW)
		put(w, C + p + Vector3(0, h * 0.5, 0))
		# 벽 위 나무 띠
		var cap := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(seg, 0.14, WALL_T + 0.12)
		cap.mesh = cb
		cap.material_override = wood
		cap.rotation.y = w.rotation.y
		put(cap, C + p + Vector3(0, h + 0.07, 0))
		# 9조각마다 나무 기둥
		if i % 9 == 4:
			var pl := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.45, h + 0.45, WALL_T + 0.25)
			pl.mesh = pb
			pl.material_override = wood
			pl.rotation.y = w.rotation.y
			put(pl, C + p + Vector3(0, (h + 0.45) * 0.5, 0))
			if dir.z < 0.2:
				model("dungeon/torch_mounted", C + R(dir) * (R_HALL - 0.05) + Vector3(0, 1.1, 0), 0.8, rad_to_deg(-a) - 90.0 + YAW)
	# 문틀 기둥 (문 양옆)
	for gx: float in [-GATE_X, GATE_X]:
		for sx: float in [-1.0, 1.0]:
			var x := gx + sx * GATE_W * 0.5
			var zz := -sqrt(maxf(0.0, pow(R_HALL + WALL_T * 0.5, 2) - x * x))
			var gp := MeshInstance3D.new()
			var gb := BoxMesh.new()
			gb.size = Vector3(0.5, WALL_H_BACK + 0.6, WALL_T + 0.3)
			gp.mesh = gb
			gp.material_override = wall_mat
			gp.rotation.y = deg_to_rad(YAW)
			put(gp, L(Vector3(x, (WALL_H_BACK + 0.6) * 0.5, zz)))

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

func _talk_alchemist() -> void:
	if not bool(Game.p.get("met_alchemist", false)):
		Game.p["met_alchemist"] = true
		Game.save()
		main.hud.show_dialog("연금술사", "상인한테서 물약을 사던 시절은 끝났네. 이제 물약은 내가 달이지.\n미궁에서 혈빛 약초와 생명의 이끼를 모아 오게. 정예 놈들이 지닌 마물의 정수가 있으면 더 진한 것도 만들 수 있네.\n\n· 하급 치유 물약: 혈빛 약초 2 · 생명의 이끼 1 → 10초 동안 최대 생명 15%\n· 중급 치유 물약: 혈빛 약초 3 · 생명의 이끼 2 · 마물의 정수 1 → 10초 동안 25%\n· 재료는 창고와 가방에서 알아서 꺼내 쓴다. 미궁 안에서는 못 만든다.\n· 마시면 10초 동안 나눠 회복되고, 맞아도 끊기지 않는다. 다음 물약까지 60초.", [["물약 만들기", Callable(main.hud, "show_alchemy")], ["나중에", Callable()]])
		return
	main.hud.show_alchemy()

func _talk_morkan() -> void:
	if not bool(Game.p.get("met_morkan", false)):
		Game.p["met_morkan"] = true
		Game.save()
		main.hud.show_dialog("영혼 제련사 모르칸", "그대가 가져온 것은 죽은 자의 영혼이 아니다. 아직 꺼지지 않은 힘이지.\n랜턴을 내게 건네라. 그 영혼을 그대 장비 자리에 깃들게 해 주마.\n…물론 공짜는 아니다. 내 솜씨는 비싸거든. 골드 냄새가 나야 손이 움직이지.\n\n· 미궁에서 몬스터를 쓰러뜨리거나 새 층에 처음 내려서면 영혼이 모인다.\n· 살아서 나와야 영혼이 랜턴에 굳는다. 쓰러지면 그 판의 영혼은 흩어진다.\n· 영혼은 무기·갑옷·투구·반지 자리에 깃들어 그 자리에 낀 장비를 키운다. 죽어도 사라지지 않는다.\n· 넣을 때마다 영혼과 함께 내 보수(골드)를 받는다. 4단계부터는 영혼 구슬도 가져와야 한다.", [["랜턴 강화", Callable(main.hud, "show_lantern")], ["나중에", Callable()]])
		return
	main.hud.show_lantern()

func _talk_trainer() -> void:
	main.hud.show_dialog("교관", "기본만 알려 주지.\n\n· 땅을 찍으면 이동, 몬스터를 찍으면 따라가 벤다.\n· Q W E R 은 기술. 몬스터 발밑의 붉은 예고를 보고 비켜서라.\n· 미궁에서는 랜턴 기름이 곧 시간이다. 다 타기 전에 탈출구를 찾아라.\n· 살아서 나와야 주운 것이 네 것이 된다. 쓰러지면 들고 간 것을 전부 잃는다.\n· 가방은 칸이 정해져 있고 물건마다 크기가 다르다. 칸에 맞게 잘 채워라. 장비는 주로 보물 방 상자에서 나온다.\n· 쓰러지면 걸친 장비까지 다 잃는다. 맨몸이면 잡화점에서 초심자 장비를 사 입어라.\n· 미궁 안에서는 몬스터를 잡아 「미궁 레벨」을 올리고 능력을 고른다. 그 능력은 나오면 사라진다.\n· 살아서 탈출해야 메인 경험치를 얻는다. 메인 레벨이 오르면 여기서 탐사에 쓸 능력(가방·기름·물약 등)을 올려 주지.\n· 싸움 힘은 영혼 제련사 모르칸에게 가서 소울 랜턴에 영혼을 새겨 키워라.\n· 금 간 바닥은 매복 자리다. 바닥의 가시·발판·불구멍도 잘 보고 다녀라.\n· 욕심이 나면 「내려가는 길」로 더 깊이 가라. 층수만큼 버겁고, 그만큼 좋은 물건이 나온다. 갈림길의 「?」는 들어가 봐야 안다.", [["능력 올리기 (포인트 %d)" % Game.skill_points(), Callable(main.hud, "show_skills")], ["알겠습니다", Callable()]])
