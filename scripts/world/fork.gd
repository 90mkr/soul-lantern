class_name ForkZone
extends DungeonZone
## 갈림길. 「내려가는 길」로 들어오면 나오는 작은 맵: 왼쪽·오른쪽 두 갈래 중 하나를 골라 간다.
## (12-02 팀장님) 두 길 모두 무작위: 미궁·상인·무덤지기·보물 창고·등불 샘 중 서로 다른 둘.
## 길마다 이름이 보일 수도, 「?」로 가려져 있을 수도 있다 (각각 50%). Game.go_deeper()가 미리 정해 둔다 (raid["fork"]).
## 화면이 대각선 시점이라, 화면에서 왼쪽 위 = 서쪽(-x) 길, 오른쪽 위 = 북쪽(-z) 길이다.

func build() -> void:
	zone_id = "fork"
	is_dark = true
	calm = true   # 여기서는 기름이 줄지 않는다: 천천히 고르면 된다
	title = "갈림길 · %d층으로 내려가는 길" % Game.depth()
	env_cfg = _dungeon_env()
	env_cfg["fog_density"] = 0.0
	env_cfg["ambient_energy"] = 0.6
	init_grid(22, 22, true)
	block_rect(12, 12, 19, 19, false)   # 들어온 자리
	block_rect(7, 13, 12, 18, false)    # 왼쪽 길 (화면 왼쪽 위)
	block_rect(13, 7, 18, 12, false)    # 오른쪽 길 (화면 오른쪽 위)
	spawn = Vector3(15.5, 0, 15.5)
	cam_bias = Vector3(-2.6, 0, -2.6)   # 화면을 조금 위로 올려 두 길이 한눈에 들어오게
	var left := Vector3(10.0, 0, 15.5)
	var right := Vector3(15.5, 0, 10.0)
	var fk: Array = Game.raid.get("fork", [])
	if fk.size() != 2:
		# 옛 저장: 한쪽은 미궁(보임), 다른 쪽은 「?」
		var sp_kind := String(Game.raid.get("special", "shop"))
		if sp_kind == "maze" or not Game.SPECIALS.has(sp_kind):
			sp_kind = "shop"
		fk = [{"kind": "maze", "shown": true}, {"kind": sp_kind, "shown": false}]
		if not bool(Game.raid.get("maze_left", true)):
			fk.reverse()
		Game.raid["fork"] = fk
	_door(left, 0, fk[0])
	_door(right, 1, fk[1])
	# 갈림목 등불
	if Zone.has_models():
		model("grave/lantern_standing", Vector3(12.6, 0, 12.6), 1.0)
	_glow(Vector3(12.9, 1.4, 12.9), Color(1.0, 0.8, 0.5), 1.3, 8.0)
	_glow(spawn + Vector3(0, 2.6, 0), Color(0.8, 0.85, 1.0), 0.7, 9.0)
	for bp: Vector3 in [Vector3(17.6, 0.05, 13.4), Vector3(13.6, 0.05, 17.5), Vector3(10.2, 0.05, 16.9), Vector3(16.8, 0.05, 10.4)]:
		if Zone.has_models():
			model(["grave/bone_A", "grave/skull", "grave/ribcage", "grave/bone_B"][_hash(bp) % 4], bp, 0.45, float(_hash(bp) % 360))
	_build_meshes()

func _glow(pos: Vector3, c: Color, e: float, r: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	put(l, pos)

func _door(pos: Vector3, idx: int, d: Dictionary) -> void:
	var kind := String(d["kind"])
	var shown := bool(d["shown"])
	# 보이는 미궁 = 푸른빛 / 보이는 특별한 방 = 금빛 / 가려진 길 = 보랏빛
	var c := Color(0.8, 0.5, 1.0)
	if shown:
		c = Color(0.55, 0.8, 1.0) if kind == "maze" else Color(1.0, 0.82, 0.45)
	portal_visual(pos, c)
	# 글자는 멀리서도, 안 쳐다봐도 항상 보인다 (고르는 맵이므로)
	var nm := Game.fork_name(kind)
	if not shown:
		add_label(pos + Vector3(0, 2.5, 0), "?", c.lightened(0.25), 50, true, "무엇이 있을지 모른다")
		add_interact(pos, 2.3, "「?」로 들어가기", Callable(main, "enter_fork").bind(idx))
	elif kind == "maze":
		add_label(pos + Vector3(0, 2.5, 0), "미궁", c.lightened(0.25), 36, true, "%d층" % Game.depth())
		add_interact(pos, 2.3, "「미궁」으로 들어가기 (%d층)" % Game.depth(), Callable(main, "enter_fork").bind(idx))
	else:
		add_label(pos + Vector3(0, 2.5, 0), nm, c.lightened(0.25), 30, true, "들른 뒤 %d층 미궁으로" % Game.depth())
		add_interact(pos, 2.3, "「%s」%s 들어가기" % [nm, "로" if kind == "vault" else "으로"], Callable(main, "enter_fork").bind(idx))
