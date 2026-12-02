class_name TestZone
extends DungeonZone
## 시험방 (12-02 팀장님): 디버그로만 들어오는 빈 방. 몬스터·함정·상자 없이 시작하고, 디버그 패널로 불러내 시험한다.
## 규칙(시야·전투·랜턴 기믹)은 미궁과 같다. 기름은 줄지 않고(Game.debug_oil_hold) 탈출구가 없다.
## 방 30×30m. 구석마다 덤불 · 얕은 물 · 흐르는 물 · 늪을 미리 놓아 둔다 (물은 한꺼번에 그리는 구조라 나중에 못 놓음)

const ROOM := 30
const PAD := 5

func build() -> void:
	zone_id = "dungeon"   # 미궁 규칙을 그대로 쓴다
	is_dark = true
	calm = false
	title = "시험방"
	env_cfg = _dungeon_env()
	env_cfg["fog_density"] = 0.0
	init_grid(ROOM + PAD * 2, ROOM + PAD * 2, true)
	block_rect(PAD, PAD, PAD + ROOM, PAD + ROOM, false)
	_snap_walls()
	var mid := float(PAD) + float(ROOM) * 0.5
	spawn = Vector3(mid, 0, mid)
	# 지형 견본: 왼쪽 위 덤불 4×4 · 오른쪽 위 얕은 물 5×4 · 그 아래 흐르는 물 6×2
	bush_n += 1
	for zc in range(PAD + 3, PAD + 7):
		for x in range(PAD + 3, PAD + 7):
			set_terrain(x, zc, T_BUSH, Vector3.ZERO, bush_n)
	for zc in range(PAD + 3, PAD + 7):
		for x in range(PAD + ROOM - 8, PAD + ROOM - 3):
			set_terrain(x, zc, T_SHALLOW)
	for zc in range(PAD + 9, PAD + 11):
		for x in range(PAD + ROOM - 9, PAD + ROOM - 3):
			set_terrain(x, zc, T_STREAM, Vector3(-1, 0, 0))
	# 왼쪽 아래 늪 4×4
	for zc in range(PAD + ROOM - 8, PAD + ROOM - 4):
		for x in range(PAD + 3, PAD + 7):
			set_terrain(x, zc, T_SWAMP)
	finish_terrain()
	# 네 구석과 가운데에 은은한 빛
	for tp: Vector3 in [Vector3(PAD + 1.5, 0, PAD + 1.5), Vector3(PAD + ROOM - 1.5, 0, PAD + 1.5), Vector3(PAD + 1.5, 0, PAD + ROOM - 1.5), Vector3(PAD + ROOM - 1.5, 0, PAD + ROOM - 1.5)]:
		if Zone.has_models():
			model("dungeon/torch_lit", tp + Vector3(0, 0.4, 0), 0.7)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.4)
		l.light_energy = 1.0
		l.omni_range = 7.0
		put(l, tp + Vector3(0, 1.4, 0))
		torches.append(tp)
	_build_meshes()
